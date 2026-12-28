// Copyright (c) 2026 OPTIKEY LTD (UK company number 11854839) - All Rights Reserved
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text.RegularExpressions;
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

            Assert.That(letters, Is.EquivalentTo("abcdefghilmnopqrstuvz".Select(c => c.ToString())));
        }

        [Test]
        public void HomePageCanSpeakAndDeleteButNotLeaveTheKeyboard()
        {
            var actions = Commands(LoadAll()[HomeFile]).OfType<DynamicAction>().Select(a => a.Value);

            Assert.That(actions, Is.EquivalentTo(new[] { "Speak", "BackOne" }));
        }

        [Test]
        public void EveryPageHasOneDeleteKeyAtTheBottomCentre()
        {
            foreach (var page in LoadAll())
            {
                var delete = page.Value.Content.Items.OfType<XmlDynamicKey>()
                    .Single(k => k.Commands.OfType<DynamicAction>().Any(a => a.Value == "BackOne"));

                Assert.That(new[] { delete.Row, delete.Col, delete.Width, delete.Height },
                    Is.EqualTo(new[] { 7, 6, 4, 2 }), page.Key);
                // Deleting must not also change page
                Assert.That(delete.Commands.Count, Is.EqualTo(1), page.Key);
            }
        }

        [Test]
        public void EveryDigitCanBeTypedExactlyOnce()
        {
            var digits = LoadAll().Values.SelectMany(Commands).OfType<DynamicText>()
                .Select(t => t.Value)
                .Where(v => v.Length == 1 && char.IsDigit(v[0]));

            Assert.That(digits, Is.EquivalentTo("0123456789".Select(c => c.ToString())));
        }

        [Test]
        public void GroupPagesHaveAGroupInEveryCornerAndNoSingleCharacters()
        {
            foreach (var page in LoadAll())
            {
                var commands = Commands(page.Value).ToList();
                var links = commands.OfType<DynamicLink>().Count();
                if (links == 0) continue; // last level: single characters, corners may be empty

                Assert.That(links, Is.EqualTo(4), page.Key);
                Assert.That(commands.OfType<DynamicText>().Select(t => t.Value), Is.All.EqualTo(" "), page.Key);
            }
        }

        [Test]
        public void PagesWithTwoCharactersUseOppositeCorners()
        {
            foreach (var page in LoadAll())
            {
                var characters = page.Value.Content.Items.OfType<XmlDynamicKey>()
                    .Where(k => k.Commands.OfType<DynamicText>().Any(t => t.Value != " "))
                    .ToList();
                if (characters.Count != 2) continue;

                Assert.That(characters[0].Row, Is.Not.EqualTo(characters[1].Row), page.Key);
                Assert.That(characters[0].Col, Is.Not.EqualTo(characters[1].Col), page.Key);
            }
        }

        [Test]
        public void OnlyStandardLettersDigitsAndSpaceCanBeTyped()
        {
            var texts = LoadAll().Values.SelectMany(Commands).OfType<DynamicText>().Select(t => t.Value);

            Assert.That(texts, Is.All.Matches<string>(v => Regex.IsMatch(v, "^[a-z0-9 ]$")));
        }

        [Test]
        public void EveryPageHasOneSpaceKeyAboveTheCentre()
        {
            foreach (var page in LoadAll())
            {
                var space = page.Value.Content.Items.OfType<XmlDynamicKey>()
                    .Single(k => k.Commands.OfType<DynamicText>().Any(t => t.Value == " "));

                Assert.That(new[] { space.Row, space.Col, space.Width, space.Height },
                    Is.EqualTo(new[] { 2, 7, 2, 1 }), page.Key);
            }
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
