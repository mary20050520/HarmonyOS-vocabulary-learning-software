import HomePagesTest from './HomePages.test'
import NewsTest from './News.test'
import abilityTest from './Ability.test';

export default function testsuite() {
  abilityTest();
  NewsTest()
  HomePagesTest()
}