// Copyright (c) 2026 OPTIKEY LTD (UK company number 11854839) - All Rights Reserved
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Xml.Serialization;
using JuliusSweetland.OptiKey.Models;
using NUnit.Framework;

namespace JuliusSweetland.OptiKey.UnitTests.Models
{
    [TestFixture]
    public class FourCornersKeyboardTests
    {
        private const string HomeFile = "QA-Home.xml";

        private static string Folder
        {
            // bin\Debug -> UnitTests -> src -> repository root
            get { return Path.GetFullPath(Path.Combine(TestContext.CurrentContext.TestDirectory,
                @"..\..\..\..\keyboards\QuattroAngoli")); }
        }

        private static Dictionary<string, XmlKeyboard> LoadAll()
        {
            return Directory.GetFiles(Folder, "*.xml")
                .ToDictionary(Path.GetFileName, XmlKeyboard.ReadFromFile);
        }

        private static IEnumerable<XmlDynamicKey> Commands(XmlKeyboard keyboard)
        {
            return keyboard.Content.Items.OfType<XmlDynamicKey>().SelectMany(k => k.Commands);
        }

        [TestCase("<Keyboard />", false)]
        [TestCase("<Keyboard><PersistScratchpad>True</PersistScratchpad></Keyboard>", true)]
        public void PersistScratchpadIsReadFromXmlAndOffByDefault(string xml, bool expected)
        {
            var serializer = new XmlSerializer(typeof(XmlKeyboard));
            using (var reader = new StringReader(xml))
            {
                var keyboard = (XmlKeyboard)serializer.Deserialize(reader);

                Assert.That(keyboard.PersistScratchpad, Is.EqualTo(expected));
            }
        }

        [Test]
        public void EveryLinkPointsToAnExistingPage()
        {
            var keyboards = LoadAll();
            var links = keyboards.Values.SelectMany(Commands).OfType<DynamicLink>().Select(l => l.Value);

            Assert.That(links, Is.Not.Empty.And.All.Matches<string>(keyboards.ContainsKey));
        }

        [Test]
        public void EveryLetterCanBeTypedExactlyOnce()
        {
            var letters = LoadAll().Values.SelectMany(Commands).OfType<DynamicText>()
                .Select(t => t.Value)
                .Where(v => v.Length == 1 && v[0] >= 'a' && v[0] <= 'z');

            Assert.That(letters, Is.EquivalentTo("abcdefghijklmnopqrstuvwxyz".Select(c => c.ToString())));
        }

        [Test]
        public void HomePageCanSpeakButNotLeaveTheKeyboard()
        {
            var actions = Commands(LoadAll()[HomeFile]).OfType<DynamicAction>().Select(a => a.Value);

            Assert.That(actions, Is.EquivalentTo(new[] { "Speak" }));
        }

        [Test]
        public void OnlyInnerPagesKeepTheScratchpadText()
        {
            foreach (var page in LoadAll())
            {
                Assert.That(page.Value.PersistScratchpad, Is.EqualTo(page.Key != HomeFile), page.Key);
            }
        }
    }
}
